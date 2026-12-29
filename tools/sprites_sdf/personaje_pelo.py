# ============================================================
#  personaje_pelo.py -- LOS PEINADOS del personaje 3D de prueba (18/12/2026, el jefe: "el pelo se ve raro"; y "el cuerpo
#  va desnudo y luego le eliges la ropa, el pelo, etc."). Los MISMOS que la pantalla de creacion (pelo_sprites.gd):
#    rapado, corto, bob (media melena), coleta, largo, mono (moño)   -- '' = calvo
#  Antes era una bola encima de la cabeza y cuatro bolitas de flequillo que se salian por todas partes. Ahora:
#    EL CASQUETE pegado al craneo, recortado por la CARA (la frente y las mejillas quedan al aire), con la linea del
#    nacimiento del pelo; EL FLEQUILLO en mechones en cuña que bajan sobre la frente; y lo que CUELGA (media melena,
#    melena, coleta) aparte, que es lo unico que asoma por debajo de un casco.
#  El color lo elige el jugador ('color_pelo').
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono
import personaje_pelo_arriba as arriba   # los que suben: punta, tupe, cresta, alborotado (y el rapado rehecho)

V = np.array
import personaje_pelo_nuevos as nuevos   # (30/12) los 8 nuevos, en su archivo
PEINADOS = ('rapado', 'corto', 'bob', 'coleta', 'largo', 'mono') + arriba.PEINADOS + nuevos.PEINADOS
CUELGA = ('bob', 'coleta', 'largo')
# la cabeza (personaje_prueba_sdf.py): centro (0, 0.2, 17.6), radios (3.75, 3.45, 3.55); la cara mira a +Y
CENTRO = V((0.0, 0.2, 17.6))


def _cara(P, frente=19.5):
    # el hueco de la CARA: por delante (y > 1.0), por debajo de la frente y entre las sienes
    return np.maximum(np.maximum(1.0 - P[:, 1], P[:, 2] - frente), np.abs(P[:, 0]) - 3.0)


# EL FLEQUILLO RECORTADO EN EL PROPIO PELO (21/12): los mechones eran conos sueltos que salian de la frente como una visera
# y rompian la curva de la cabeza al girarla. Ahora es el borde del pelo el que baja en puntas: (x, z) del borde.
# SIMETRICO (el jefe: "de un lado esta bien y del otro no"): el mismo flequillo a los dos lados, |x|. HUECOS: donde se separan
# los mechones (ahi va una raya oscura).
PUNTAS_X = (0.0, 0.6, 1.55, 2.1, 2.75, 3.05, 3.5)
PUNTAS_Z = (19.75, 18.7, 19.75, 18.75, 19.6, 18.3, 17.7)
HUECOS = ((0.0, 0.0), (1.55, 0.45))   # (x abajo, cuanto se tuerce por unidad de alto)


def _rayas(P):
    # las rayas entre mechon y mechon, desde el hueco hacia arriba
    z = P[:, 2] - 19.6
    lado = np.min([np.abs(np.abs(P[:, 0]) - x - g * z) for x, g in HUECOS], axis=0)
    return np.maximum.reduce([lado - 0.17, -z, z - 0.55, 1.0 - P[:, 1]])


def _cara_puntas(P):
    # el hueco de la cara con ese borde; por el lado, abierto hasta la patilla (de perfil el pelo tapaba el ojo)
    return np.maximum(1.0 - P[:, 1], (P[:, 2] - np.interp(np.abs(P[:, 0]), PUNTAS_X, PUNTAS_Z)) * 0.6)


def _casquete(e, grueso, frente, baja, puntas=False):
    c = lambda P: np.maximum(np.maximum(sd_elipsoide(P, CENTRO + V((0, -0.15, 0.1)),
                                                     V((3.75 + grueso, 3.45 + grueso, 3.55 + grueso))),
                                        -(_cara_puntas(P) if puntas else _cara(P, frente))), baja - P[:, 2])
    e.add(c, 'pelo', 0.0, 'pelo', 'cabeza')
    if puntas:
        fuera = lambda P: sd_elipsoide(P, CENTRO + V((0, -0.15, 0.1)), V((3.75, 3.45, 3.55)) + grueso + 0.04)
        e.add(lambda P: np.maximum(fuera(P), _rayas(P)), 'pelo_o', 0.0, 'pelo', 'cabeza')


def _cuelga(e, peinado, bajo_casco):
    tope = 17.0 if bajo_casco else 30.0
    # (18/12, el jefe: "el pelo le atraviesa la cabeza desde atras") por debajo de la BARBILLA la melena solo cae por detras
    # y por los lados: si no, asomaba por delante del cuello como una barba
    corta = lambda f: (lambda P: np.maximum.reduce([f(P), P[:, 2] - tope, np.minimum(P[:, 1] + 1.3, 16.2 - P[:, 2])]))
    if peinado == 'bob':
        f = lambda P: np.maximum(sd_elipsoide(P, CENTRO + V((0, -0.5, -0.4)), V((4.25, 3.95, 3.9))), -_cara(P, 19.5))
        e.add(corta(lambda P: np.maximum(f(P), 14.6 - P[:, 2])), 'pelo', 0.0, 'melena', 'cabeza')
    elif peinado == 'largo':
        f = lambda P: np.maximum(sd_elipsoide(P, CENTRO + V((0, -0.9, -1.6)), V((4.2, 3.6, 5.2))), -_cara(P, 19.5))
        e.add(corta(lambda P: np.maximum(f(P), 11.4 - P[:, 2])), 'pelo', 0.0, 'melena', 'cabeza')
    elif peinado == 'coleta':
        a, b, c = V((0, -3.7, 18.6)), V((0, -4.6, 16.4)), V((0, -4.3, 13.2))
        e.add(lambda P: sd_elipsoide(P, a, V((0.9, 0.8, 0.9))), 'pelo', 0.0, 'lazo', 'cabeza')
        e.add(lambda P: sd_cono(P, a + V((0, -0.3, -0.3)), b, 1.0, 1.15), 'pelo', 0.0, 'coleta', 'cabeza')
        e.add(lambda P: sd_cono(P, b, c, 1.15, 0.35), 'pelo', 0.0, 'coleta', 'cabeza')


def poner(e, peinado, casco=''):
    """casco: '' (sin casco), 'abierto' (se ve la cara: queda el flequillo y lo que cuelga) o 'cerrado' (solo lo que
    cuelga por detras)."""
    if not peinado:
        return
    if peinado in nuevos.PEINADOS:
        nuevos.poner(e, peinado, casco, _casquete)
        return
    if not casco and peinado in arriba.PEINADOS:
        arriba.poner(e, peinado)
        return
    if not casco:
        if peinado == 'rapado':
            arriba.rapado(e)
        else:
            _casquete(e, 0.32, 19.7, 15.8, puntas=True)
        if peinado == 'corto':
            e.add(lambda P: sd_cono(P, V((0.5, -0.6, 21.0)), V((1.6, 0.4, 22.7)), 0.75, 0.2), 'pelo', 0.0, 'pico',
                  'cabeza')
        if peinado == 'mono':
            e.add(lambda P: sd_elipsoide(P, V((0, -2.0, 21.6)), V((1.6, 1.5, 1.4))), 'pelo', 0.0, 'mono', 'cabeza')
    elif casco == 'abierto' and peinado not in ('rapado', 'cresta', 'tupe'):
        _casquete(e, 0.15, 19.7, 15.8, puntas=True)   # el mismo flequillo, fino para que quepa debajo del casco
    if peinado in CUELGA and not (casco == 'cerrado' and peinado == 'bob'):
        _cuelga(e, peinado, bool(casco))
